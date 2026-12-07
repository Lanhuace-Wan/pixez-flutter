/*
 * Copyright (C) 2020. by perol_notsf, All rights reserved
 *
 * This program is free software: you can redistribute it and/or modify it under
 * the terms of the GNU General Public License as published by the Free Software
 * Foundation, either version 3 of the License, or (at your option) any later version.
 *
 *  This program is distributed in the hope that it will be useful, but WITHOUT ANY
 *  WARRANTY; without even the implied warranty of MERCHANTABILITY or FITNESS
 *  FOR A PARTICULAR PURPOSE.  See the GNU General Public License for more details.
 *
 *  You should have received a copy of the GNU General Public License along with
 *  this program. If not, see <http://www.gnu.org/licenses/>.
 */

import 'package:flutter_mobx/flutter_mobx.dart';
import 'package:material_ui/material_ui.dart';
import 'package:mobx/mobx.dart';
import 'package:pixez/component/md3_common.dart';
import 'package:pixez/i18n.dart';
import 'package:pixez/main.dart';
import 'package:pixez/page/search/result_illust_list.dart';
import 'package:pixez/theme/app_tokens.dart';
import 'package:pixez/theme/foldable_layout.dart';
import 'package:pixez/utils/haptic_util.dart';

class BookTagPage extends StatefulWidget {
  const BookTagPage({super.key});

  @override
  State<BookTagPage> createState() => _BookTagPageState();
}

class _BookTagPageState extends State<BookTagPage>
    with TickerProviderStateMixin {
  bool _edit = false;
  late TabController _tabController;
  final List<TabController> _pendingDisposals = <TabController>[];
  ReactionDisposer? _tagLengthReaction;

  @override
  void initState() {
    super.initState();
    _tabController = TabController(
      length: bookTagStore.bookTagList.length,
      vsync: this,
    );
    _tagLengthReaction = reaction<int>(
      (_) => bookTagStore.bookTagList.length,
      _handleTagCountChanged,
    );
  }

  @override
  void dispose() {
    _tagLengthReaction?.call();
    _tabController.dispose();
    for (final TabController old in _pendingDisposals) {
      old.dispose();
    }
    _pendingDisposals.clear();
    super.dispose();
  }

  void _handleTagCountChanged(int nextLength) {
    if (!mounted || _tabController.length == nextLength) {
      return;
    }
    final TabController previous = _tabController;
    final int nextIndex = nextLength == 0
        ? 0
        : previous.index.clamp(0, nextLength - 1);
    final TabController next = TabController(
      initialIndex: nextIndex,
      length: nextLength,
      vsync: this,
    );
    _pendingDisposals.add(previous);
    setState(() {
      _tabController = next;
    });
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (_pendingDisposals.remove(previous)) {
        previous.dispose();
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    final l10n = I18n.of(context);
    final colorScheme = Theme.of(context).colorScheme;

    return Observer(
      builder: (_) {
        final tags = bookTagStore.bookTagList;
        final bool hasSyncedTabs =
            !_edit && tags.isNotEmpty && _tabController.length == tags.length;

        final List<Widget> actions = _edit
            ? <Widget>[
                IconButton(
                  icon: const Icon(Icons.check),
                  tooltip: l10n.save,
                  onPressed: () {
                    setState(() {
                      _edit = false;
                    });
                  },
                ),
              ]
            : hasSyncedTabs
            ? <Widget>[
                IconButton(
                  icon: const Icon(Icons.list_outlined),
                  tooltip: l10n.choice_you_like,
                  onPressed: () => _showTagJumpSheet(context, _tabController),
                ),
                IconButton(
                  icon: const Icon(Icons.edit_outlined),
                  tooltip: l10n.setting,
                  onPressed: () {
                    setState(() {
                      _edit = true;
                    });
                  },
                ),
              ]
            : const <Widget>[];

        final PreferredSizeWidget? bottomTabBar = hasSyncedTabs
            ? TabBar(
                onTap: (_) {
                  HapticUtil.selectionClick();
                },
                isScrollable: true,
                tabAlignment: TabAlignment.start,
                controller: _tabController,
                indicatorSize: TabBarIndicatorSize.label,
                tabs: [for (final tag in tags) Tab(text: tag)],
              )
            : null;

        final Widget body;
        if (tags.isEmpty) {
          // Tags are added from the tag long-press menu on the detail page;
          // without a hint the empty page looks broken.
          body = AppEmptyState(
            icon: Icons.bookmark_outline,
            title: l10n.favorited_tag,
            subtitle: l10n.favorited_tag_empty_hint,
          );
        } else if (_edit) {
          body = AppReadableContainer(
            maxWidth: 720.0,
            child: _buildTagReorderList(context, colorScheme),
          );
        } else if (hasSyncedTabs) {
          body = TabBarView(
            controller: _tabController,
            children: [for (final tag in tags) ResultIllustList(word: tag)],
          );
        } else {
          body = const Center(child: CircularProgressIndicator());
        }

        return Scaffold(
          appBar: AppBar(
            title: Text(l10n.favorited_tag),
            actions: actions,
            bottom: bottomTabBar,
          ),
          body: body,
        );
      },
    );
  }

  Future<void> _showTagJumpSheet(
    BuildContext context,
    TabController tabController,
  ) async {
    final tags = bookTagStore.bookTagList.toList();
    if (tags.isEmpty) return;
    final l10n = I18n.of(context);
    final tokens = AppTokens.of(context);
    final colorScheme = Theme.of(context).colorScheme;

    await showAppModalSheet<void>(
      context: context,
      builder: (sheetContext) {
        return ConstrainedBox(
          constraints: BoxConstraints(
            maxHeight: MediaQuery.of(sheetContext).size.height * 0.6,
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              AppSectionHeader(
                title: l10n.favorited_tag,
                padding: EdgeInsets.fromLTRB(
                  tokens.spacingLg,
                  0,
                  tokens.spacingLg,
                  tokens.spacingSm,
                ),
              ),
              Flexible(
                child: ListView.builder(
                  shrinkWrap: true,
                  itemCount: tags.length,
                  itemBuilder: (ctx, index) {
                    final tag = tags[index];
                    final isSelected = tabController.index == index;
                    return ListTile(
                      selected: isSelected,
                      selectedTileColor: colorScheme.secondaryContainer,
                      selectedColor: colorScheme.onSecondaryContainer,
                      title: Text(tag),
                      trailing: isSelected
                          ? Icon(
                              Icons.check,
                              color: colorScheme.onSecondaryContainer,
                            )
                          : null,
                      onTap: () {
                        Navigator.of(sheetContext).pop();
                        if (index < tabController.length) {
                          tabController.animateTo(index);
                        }
                      },
                    );
                  },
                ),
              ),
            ],
          ),
        );
      },
    );
  }

  Widget _buildTagReorderList(BuildContext context, ColorScheme colorScheme) {
    final items = bookTagStore.bookTagList;
    return ReorderableListView(
      onReorderItem: (int oldIndex, int newIndex) {
        setState(() {
          final item = items.removeAt(oldIndex);
          items.insert(newIndex, item);
          bookTagStore.adjustBookTag(items);
        });
      },
      children: <Widget>[
        for (int index = 0; index < items.length; index += 1)
          Dismissible(
            key: ValueKey<String>(items[index]),
            direction: DismissDirection.endToStart,
            confirmDismiss: (direction) async {
              final confirmed = await _deleteConfirm(items[index]);
              if (confirmed == true) {
                bookTagStore.unBookTag(items[index]);
              }
              return false;
            },
            background: Container(
              color: colorScheme.errorContainer,
              alignment: Alignment.centerRight,
              padding: const EdgeInsets.symmetric(horizontal: 20),
              child: Icon(
                Icons.delete_outline,
                color: colorScheme.onErrorContainer,
              ),
            ),
            child: ListTile(
              leading: const Icon(Icons.drag_handle),
              title: Text(items[index]),
              trailing: IconButton(
                icon: Icon(Icons.delete_outline, color: colorScheme.error),
                onPressed: () async {
                  final confirmed = await _deleteConfirm(items[index]);
                  if (confirmed == true) {
                    bookTagStore.unBookTag(items[index]);
                  }
                },
              ),
            ),
          ),
      ],
    );
  }

  Future<bool?> _deleteConfirm(String tag) {
    final l10n = I18n.of(context);
    return showDialog<bool>(
      context: context,
      anchorPoint: AppFoldableSpec.of(context).dialogAnchorPoint,
      builder: (dialogContext) {
        return AlertDialog(
          title: Text('${l10n.delete} $tag?'),
          actions: [
            TextButton(
              onPressed: () => Navigator.of(dialogContext).pop(false),
              child: Text(l10n.cancel),
            ),
            FilledButton(
              onPressed: () => Navigator.of(dialogContext).pop(true),
              child: Text(l10n.ok),
            ),
          ],
        );
      },
    );
  }
}
