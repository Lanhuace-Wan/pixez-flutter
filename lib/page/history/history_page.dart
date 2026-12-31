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

import 'dart:async';
import 'dart:math';

import 'package:material_ui/material_ui.dart';
import 'package:flutter_hooks/flutter_hooks.dart';
import 'package:hooks_riverpod/hooks_riverpod.dart';
import 'package:pixez/component/accessible_text_field.dart';
import 'package:pixez/component/app_state_view.dart';
import 'package:pixez/component/md3_confirmation_dialog.dart';
import 'package:pixez/component/pixiv_image.dart';
import 'package:pixez/i18n.dart';
import 'package:pixez/component/pixez_icon_button.dart';
import 'package:pixez/models/illust_persist.dart';
import 'package:pixez/page/history/history_store.dart';
import 'package:pixez/page/picture/illust_lighting_page.dart';
import 'package:pixez/page/picture/illust_store.dart';
import 'package:pixez/utils/haptic_util.dart';

class HistoryPage extends HookConsumerWidget {
  static const Duration searchDebounceDuration = Duration(milliseconds: 280);

  const HistoryPage({super.key});

  Widget buildBody(
    List<IllustPersist> data,
    WidgetRef ref, {
    String query = '',
    VoidCallback? onClearSearch,
  }) {
    if (data.isNotEmpty) {
      return LayoutBuilder(builder: (context, snapshot) {
        final rowCount = max(2, (snapshot.maxWidth / 200).floor());
        return NotificationListener<ScrollNotification>(
          onNotification: (notification) {
            if (notification.metrics.pixels >=
                notification.metrics.maxScrollExtent - 400) {
              ref.read(historyProvider.notifier).loadMore();
            }
            return false;
          },
          child: GridView.builder(
              itemCount: data.length,
              gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
                  crossAxisCount: rowCount),
              itemBuilder: (context, index) {
                return GestureDetector(
                    onTap: () {
                      HapticUtil.selectionClick();
                      Navigator.of(context, rootNavigator: true).push(
                          MaterialPageRoute(builder: (BuildContext context) {
                        return IllustLightingPage(
                            id: data[index].illustId,
                            store: IllustStore(data[index].illustId, null));
                      }));
                    },
                    onLongPress: () async {
                      HapticUtil.heavy();
                      final confirmed = await showMd3DestructiveConfirmDialog(
                        context: context,
                        title: "${I18n.of(context).delete}?",
                        confirmLabel: I18n.of(context).delete,
                      );
                      if (confirmed) {
                        ref
                            .read(historyProvider.notifier)
                            .delete(data[index].illustId);
                      }
                    },
                    child: Card(
                        margin: EdgeInsets.all(8),
                        child: PixivImage(data[index].pictureUrl)));
              }),
        );
      });
    }
    return Builder(
      builder: (context) {
        final l10n = I18n.of(context);
        final isSearching = query.trim().isNotEmpty;
        if (isSearching) {
          return AppEmptyView(
            icon: Icons.search_off_rounded,
            title: l10n.state_search_empty_title,
            message: l10n.state_search_empty_message,
            actionLabel: l10n.state_clear_search,
            actionIcon: Icons.clear_rounded,
            useTonalAction: true,
            onAction: onClearSearch,
          );
        }
        return AppEmptyView(
          icon: Icons.history_rounded,
          title: l10n.state_history_empty_title,
          message: l10n.state_history_empty_message,
        );
      },
    );
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final dataFuture = ref.watch(historyProvider);
    final textEditingController = useTextEditingController();
    final debounceTimer = useRef<Timer?>(null);
    useEffect(() {
      Future.delayed(Duration.zero, () async {
        await ref.read(historyProvider.notifier).fetch();
      });
      return () {
        debounceTimer.value?.cancel();
        debounceTimer.value = null;
      };
    }, []);

    void clearSearch() {
      debounceTimer.value?.cancel();
      debounceTimer.value = null;
      textEditingController.clear();
      ref.read(historyProvider.notifier).fetch();
    }

    return Scaffold(
      appBar: AppBar(
        title: Text(I18n.of(context).history),
        actions: <Widget>[
          PixEzIconButton(
            icon: const Icon(Icons.delete_outline),
            semanticLabel: "${I18n.of(context).delete} ${I18n.of(context).all}",
            onPressed: () {
              _cleanAll(context, ref);
            },
          ),
        ],
        bottom: PreferredSize(
          preferredSize: const Size.fromHeight(56),
          child: Padding(
            padding: const EdgeInsets.fromLTRB(16, 0, 16, 8),
            child: PixezTextFormField(
              controller: textEditingController,
              labelText: I18n.of(context).search,
              hintText: I18n.of(context).search_word_hint,
              compact: true,
              filled: true,
              isDense: true,
              border: OutlineInputBorder(
                borderRadius: BorderRadius.circular(28),
                borderSide: BorderSide.none,
              ),
              prefixIcon: const Icon(Icons.search),
              suffixIcon: ValueListenableBuilder<TextEditingValue>(
                valueListenable: textEditingController,
                builder: (context, value, _) {
                  if (value.text.isEmpty) {
                    return const SizedBox.shrink();
                  }
                  return PixEzIconButton(
                    icon: const Icon(Icons.close),
                    semanticLabel: I18n.of(context).cancel,
                    onPressed: clearSearch,
                  );
                },
              ),
              onChanged: (word) {
                debounceTimer.value?.cancel();
                debounceTimer.value = null;
                final trimmed = word.trim();
                if (trimmed.isEmpty) {
                  ref.read(historyProvider.notifier).fetch();
                  return;
                }
                debounceTimer.value = Timer(searchDebounceDuration, () {
                  debounceTimer.value = null;
                  ref.read(historyProvider.notifier).search(trimmed);
                });
              },
            ),
          ),
        ),
      ),
      body: buildBody(
        dataFuture.data,
        ref,
        query: dataFuture.word,
        onClearSearch: clearSearch,
      ),
    );
  }

  Future<void> _cleanAll(BuildContext context, WidgetRef ref) async {
    final confirmed = await showMd3DestructiveConfirmDialog(
      context: context,
      title: "${I18n.of(context).delete} ${I18n.of(context).all}?",
      confirmLabel: I18n.of(context).delete,
    );
    if (confirmed) {
      ref.read(historyProvider.notifier).deleteAll();
    }
  }
}
