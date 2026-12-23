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

import 'package:flutter_hooks/flutter_hooks.dart';
import 'package:hooks_riverpod/hooks_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:pixez/component/md3_common.dart';
import 'package:pixez/component/pixiv_image.dart';
import 'package:pixez/er/leader.dart';
import 'package:pixez/i18n.dart';
import 'package:pixez/main.dart';
import 'package:pixez/models/illust_persist.dart';
import 'package:pixez/page/history/history_store.dart';
import 'package:pixez/page/novel/history/novel_history_page.dart';
import 'package:pixez/page/picture/illust_lighting_page.dart';
import 'package:pixez/page/picture/illust_store.dart';
import 'package:pixez/theme/app_tokens.dart';
import 'package:pixez/theme/foldable_layout.dart';
import 'package:pixez/utils/haptic_util.dart';

class HistoryPage extends HookConsumerWidget {
  const HistoryPage({super.key, this.initialTabIndex = 0, this.autoFetch = true});

  final int initialTabIndex;
  final bool autoFetch;

  Widget _buildIllustHistoryTab(
    BuildContext context,
    List<IllustPersist> data,
    TextEditingController searchController,
    WidgetRef ref,
  ) {
    final l10n = I18n.of(context);
    final tokens = AppTokens.of(context);
    final colorScheme = Theme.of(context).colorScheme;
    final textTheme = Theme.of(context).textTheme;
    final isEInk = userSetting.isEInkMode;
    final reIllust = data.reversed.toList();

    return Column(
      children: [
        DecoratedBox(
          decoration: BoxDecoration(
            color: colorScheme.surface,
            border: Border(
              bottom: BorderSide(
                color: colorScheme.outlineVariant.withValues(
                  alpha: isEInk ? 1.0 : 0.45,
                ),
              ),
            ),
          ),
          child: AppReadableContainer(
            maxWidth: 720,
            padding: EdgeInsets.symmetric(
              horizontal: tokens.spacingLg,
              vertical: tokens.spacingSm,
            ),
            child: SizedBox(
              height: 44,
              child: ValueListenableBuilder<TextEditingValue>(
                valueListenable: searchController,
                builder: (context, value, _) {
                  return TextField(
                    controller: searchController,
                    onChanged: (word) {
                      if (word.trim().isNotEmpty) {
                        ref.read(historyProvider.notifier).search(word.trim());
                      } else {
                        ref.read(historyProvider.notifier).fetch();
                      }
                    },
                    style: textTheme.bodyMedium?.copyWith(
                      color: colorScheme.onSurface,
                    ),
                    decoration: InputDecoration(
                      prefixIcon: const Icon(Icons.search, size: 20),
                      hintText: l10n.search_word_hint,
                      isDense: true,
                      filled: true,
                      fillColor: colorScheme.surfaceContainerHigh,
                      contentPadding: EdgeInsets.symmetric(
                        horizontal: tokens.spacingMd,
                        vertical: 10,
                      ),
                      border: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(tokens.radiusFull),
                        borderSide: isEInk
                            ? BorderSide(color: colorScheme.outline)
                            : BorderSide.none,
                      ),
                      enabledBorder: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(tokens.radiusFull),
                        borderSide: isEInk
                            ? BorderSide(color: colorScheme.outline)
                            : BorderSide.none,
                      ),
                      focusedBorder: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(tokens.radiusFull),
                        borderSide: isEInk
                            ? BorderSide(color: colorScheme.primary, width: 1.5)
                            : BorderSide.none,
                      ),
                      suffixIcon: value.text.isNotEmpty
                          ? IconButton(
                              visualDensity: VisualDensity.compact,
                              icon: const Icon(Icons.close, size: 18),
                              tooltip: l10n.clear,
                              onPressed: () {
                                searchController.clear();
                                ref.read(historyProvider.notifier).fetch();
                              },
                            )
                          : null,
                    ),
                  );
                },
              ),
            ),
          ),
        ),
        Expanded(
          child: reIllust.isEmpty
              ? AppEmptyState(
                  icon: Icons.history,
                  title: l10n.history_record,
                  subtitle: l10n.no_more_data,
                )
              : LayoutBuilder(
                  builder: (context, constraints) {
                    final rowCount = AppFoldableSpec.waterfallCrossAxisCount(
                      constraints.maxWidth,
                      minColumns: 2,
                    );
                    return GridView.builder(
                      padding: EdgeInsets.all(tokens.spacingSm),
                      itemCount: reIllust.length,
                      gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
                        crossAxisCount: rowCount,
                        mainAxisSpacing: tokens.spacingSm,
                        crossAxisSpacing: tokens.spacingSm,
                      ),
                      itemBuilder: (context, index) {
                        final item = reIllust[index];
                        return Card(
                          elevation: 0,
                          color: colorScheme.surfaceContainerLow,
                          margin: EdgeInsets.zero,
                          clipBehavior: Clip.antiAlias,
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(
                              tokens.radiusMd,
                            ),
                            side: isEInk
                                ? BorderSide(color: colorScheme.outline)
                                : BorderSide.none,
                          ),
                          child: InkWell(
                            onTap: () {
                              HapticUtil.selectionClick();
                              Leader.push(
                                context,
                                IllustLightingPage(
                                  id: item.illustId,
                                  store: IllustStore(item.illustId, null),
                                ),
                                rootNavigator: true,
                              );
                            },
                            onLongPress: () async {
                              HapticUtil.heavy();
                              final result = await showDialog<bool>(
                                context: context,
                                anchorPoint: AppFoldableSpec.of(
                                  context,
                                ).dialogAnchorPoint,
                                builder: (dialogContext) {
                                  return AlertDialog(
                                    title: Text('${I18n.of(dialogContext).delete}?'),
                                    actions: <Widget>[
                                      TextButton(
                                        child: Text(I18n.of(dialogContext).cancel),
                                        onPressed: () {
                                          Navigator.of(dialogContext).pop(false);
                                        },
                                      ),
                                      FilledButton(
                                        child: Text(I18n.of(dialogContext).ok),
                                        onPressed: () {
                                          Navigator.of(dialogContext).pop(true);
                                        },
                                      ),
                                    ],
                                  );
                                },
                              );
                              if (result == true) {
                                ref
                                    .read(historyProvider.notifier)
                                    .delete(item.illustId);
                              }
                            },
                            child: PixivImage(
                              item.pictureUrl,
                              fit: BoxFit.cover,
                            ),
                          ),
                        );
                      },
                    );
                  },
                ),
        ),
      ],
    );
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = I18n.of(context);
    final dataFuture = ref.watch(historyProvider);
    final textEditingController = useTextEditingController();

    useEffect(() {
      if (!autoFetch) return null;
      Future.delayed(Duration.zero, () async {
        try {
          await ref.read(historyProvider.notifier).fetch();
        } catch (_) {}
      });
      return null;
    }, [autoFetch]);

    return DefaultTabController(
      length: 2,
      initialIndex: initialTabIndex.clamp(0, 1),
      child: Builder(
        builder: (tabContext) {
          return Scaffold(
            appBar: AppBar(
              title: Text(l10n.history_record),
              actions: <Widget>[
                IconButton(
                  icon: const Icon(Icons.delete_sweep_outlined),
                  tooltip: l10n.clear,
                  onPressed: () => _cleanAll(
                    tabContext,
                    ref,
                    DefaultTabController.of(tabContext).index,
                  ),
                ),
              ],
              bottom: TabBar(
                onTap: (_) => HapticUtil.selectionClick(),
                tabs: <Widget>[
                  Tab(text: l10n.illust),
                  Tab(text: l10n.novel),
                ],
              ),
            ),
            body: TabBarView(
              children: <Widget>[
                _buildIllustHistoryTab(
                  tabContext,
                  dataFuture.data,
                  textEditingController,
                  ref,
                ),
                NovelHistoryBody(autoFetch: autoFetch),
              ],
            ),
          );
        },
      ),
    );
  }

  Future<void> _cleanAll(
    BuildContext context,
    WidgetRef ref,
    int activeTabIndex,
  ) async {
    final l10n = I18n.of(context);
    final result = await showDialog<bool>(
      context: context,
      anchorPoint: AppFoldableSpec.of(context).dialogAnchorPoint,
      builder: (dialogContext) {
        return AlertDialog(
          title: Text(l10n.clean_history),
          content: Text('${l10n.delete} ${l10n.all}?'),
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
      if (activeTabIndex == 1) {
        await novelHistoryStore.deleteAll();
      } else {
        await ref.read(historyProvider.notifier).deleteAll();
      }
    }
  }
}
