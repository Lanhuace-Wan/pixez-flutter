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

import 'package:material_ui/material_ui.dart';
import 'package:flutter_mobx/flutter_mobx.dart';
import 'package:pixez/component/md3_confirmation_dialog.dart';
import 'package:pixez/i18n.dart';
import 'package:pixez/component/pixez_icon_button.dart';
import 'package:pixez/main.dart';
import 'package:pixez/page/search/result_illust_list.dart';
import 'package:pixez/utils/haptic_util.dart';

class BookTagPage extends StatefulWidget {
  @override
  _BookTagPageState createState() => _BookTagPageState();
}

class _BookTagPageState extends State<BookTagPage>
    with TickerProviderStateMixin {
  bool edit = false;

  late TabController _tabController;

  @override
  void initState() {
    _tabController =
        TabController(length: bookTagStore.bookTagList.length, vsync: this);
    super.initState();
  }

  @override
  void dispose() {
    _tabController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    if (edit) {
      return Observer(
        builder: (context) {
          return Scaffold(
            appBar: AppBar(
              leading: PixEzIconButton(
                semanticLabel: I18n.of(context).close,
                icon: const Icon(Icons.close),
                onPressed: () {
                  setState(() {
                    edit = false;
                  });
                },
              ),
              title: Text(I18n.of(context).favorited_tag),
              actions: [
                PixEzIconButton(
                  semanticLabel: I18n.of(context).save,
                  icon: const Icon(Icons.save),
                  onPressed: () {
                    setState(() {
                      edit = false;
                    });
                  },
                ),
              ],
            ),
            body: _buildTagChip(),
          );
        },
      );
    }
    return Observer(builder: (_) {
      if (_tabController.length != bookTagStore.bookTagList.length) {
        var index = (_tabController.index >= bookTagStore.bookTagList.length)
            ? bookTagStore.bookTagList.length - 1
            : _tabController.index;
        index = (index < 0) ? 0 : index;
        _tabController.dispose();
        _tabController = TabController(
            initialIndex: index,
            length: bookTagStore.bookTagList.length,
            vsync: this);
      }
      if (bookTagStore.bookTagList.isEmpty) {
        // Tags are added from the tag long-press menu on the detail page;
        // without a hint the empty page looks broken.
        return Scaffold(
          appBar: AppBar(
            title: Text(I18n.of(context).favorited_tag),
          ),
          body: Center(
            child: Padding(
              padding: const EdgeInsets.all(24.0),
              child: Text(
                I18n.of(context).favorited_tag_empty_hint,
                textAlign: TextAlign.center,
              ),
            ),
          ),
        );
      }
      return Scaffold(
        appBar: AppBar(
          title: Text(I18n.of(context).favorited_tag),
          bottom: TabBar(
            onTap: (i) {
              HapticUtil.selectionClick();
            },
            isScrollable: true,
            tabAlignment: TabAlignment.start,
            controller: _tabController,
            indicatorSize: TabBarIndicatorSize.label,
            tabs: [
              for (var i in bookTagStore.bookTagList)
                Tab(
                  text: i,
                )
            ],
          ),
          actions: [
            PixEzIconButton(
              semanticLabel: I18n.of(context).edit,
              icon: const Icon(Icons.edit),
              onPressed: () {
                setState(() {
                  edit = true;
                });
              },
            ),
            Builder(
              builder: (context) {
                return PixEzIconButton(
                  semanticLabel:
                      MaterialLocalizations.of(context).openAppDrawerTooltip,
                  icon: const Icon(Icons.menu),
                  onPressed: () {
                    Scaffold.of(context).openEndDrawer();
                  },
                );
              },
            ),
          ],
        ),
        body: TabBarView(controller: _tabController, children: [
          for (var j in bookTagStore.bookTagList)
            ResultIllustList(
              word: j,
            )
        ]),
        endDrawer: AnimatedBuilder(
          animation: _tabController,
          builder: (context, _) {
            return NavigationDrawer(
              selectedIndex: _tabController.index,
              onDestinationSelected: (index) {
                HapticUtil.selectionClick();
                _tabController.animateTo(index);
                Navigator.of(context).pop();
              },
              children: [
                Padding(
                  padding: const EdgeInsets.fromLTRB(28, 16, 16, 10),
                  child: Text(
                    I18n.of(context).favorited_tag,
                    style: Theme.of(context).textTheme.titleSmall,
                  ),
                ),
                for (final tag in bookTagStore.bookTagList)
                  NavigationDrawerDestination(
                    icon: const Icon(Icons.label_outline),
                    selectedIcon: const Icon(Icons.label),
                    label: Text(tag),
                  ),
              ],
            );
          },
        ),
      );
    });
  }

  Widget _buildTagChip() {
    final _items = bookTagStore.bookTagList;
    final colorScheme = Theme.of(context).colorScheme;
    return ReorderableListView(
      children: <Widget>[
        for (int index = 0; index < _items.length; index += 1)
          Dismissible(
            key: Key(_items[index]),
            onDismissed: (direction) {
              setState(() {
                _items.removeAt(index);
              });
            },
            confirmDismiss: (direction) async {
              await _deleteConfirm(_items[index]);
              return null;
            },
            background: Container(
              color: colorScheme.errorContainer,
              child: Icon(
                Icons.delete,
                color: colorScheme.onErrorContainer,
              ),
            ),
            child: ListTile(
              key: Key('$index'),
              title: Text('${_items[index]}'),
            ),
          ),
      ],
      onReorder: (int oldIndex, int newIndex) {
        setState(() {
          if (oldIndex < newIndex) {
            newIndex -= 1;
          }
          final item = _items.removeAt(oldIndex);
          _items.insert(newIndex, item);
          bookTagStore.adjustBookTag(_items);
        });
      },
    );
  }

  Future _deleteConfirm(String i) async {
    final confirmed = await showMd3DestructiveConfirmDialog(
      context: context,
      title: "${I18n.of(context).delete} $i?",
      confirmLabel: I18n.of(context).delete,
    );
    if (confirmed) {
      bookTagStore.unBookTag(i);
    }
  }
}
