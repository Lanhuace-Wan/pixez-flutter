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

import 'package:pixez/er/toaster.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter/services.dart';
import 'package:flutter_mobx/flutter_mobx.dart';
import 'package:pixez/component/accessible_text_field.dart';
import 'package:pixez/component/pixez_fab.dart';
import 'package:pixez/component/pixez_icon_button.dart';
import 'package:pixez/er/leader.dart';
import 'package:pixez/i18n.dart';
import 'package:pixez/page/picture/illust_lighting_page.dart';
import 'package:pixez/page/saucenao/sauce_store.dart';
import 'package:pixez/page/search/component/numeric_id_shortcuts.dart';
import 'package:pixez/page/search/result_page.dart';
import 'package:pixez/page/search/suggest/suggestion_store.dart';
import 'package:pixez/page/soup/soup_page.dart';
import 'package:pixez/page/user/users_page.dart';
import 'package:pixez/utils/haptic_util.dart';

class SearchSuggestionPage extends StatefulWidget {
  static const Duration searchDebounceDuration = Duration(milliseconds: 280);

  final String? preword;

  const SearchSuggestionPage({Key? key, this.preword}) : super(key: key);

  @override
  _SearchSuggestionPageState createState() => _SearchSuggestionPageState();
}

class _SearchSuggestionPageState extends State<SearchSuggestionPage> {
  late TextEditingController _filter;
  late SuggestionStore _suggestionStore;
  late SauceStore _sauceStore;
  FocusNode focusNode = FocusNode();
  final tagGroup = [];
  bool idV = false;
  Timer? _debounceTimer;

  @override
  void initState() {
    idV = widget.preword != null && int.tryParse(widget.preword!) != null;
    _suggestionStore = SuggestionStore();
    _sauceStore = SauceStore();
    _sauceStore.observableStream.listen((event) {
      if (event != null && _sauceStore.results.isNotEmpty) {
        Navigator.of(context).push(MaterialPageRoute(
            builder: (context) => PageView(
                  children: _sauceStore.results
                      .map((element) => IllustLightingPage(id: element))
                      .toList(),
                )));
      } else {
        Toaster.showText(I18n.ofContext().no_result);
      }
    });
    var query = widget.preword ?? '';
    _filter = TextEditingController(text: query);
    var tags = query
        .split(" ")
        .map((e) => e.trim())
        .takeWhile((value) => value.isNotEmpty);
    if (tags.length > 1) tagGroup.addAll(tags);
    super.initState();
  }

  void _cancelPendingSearch({bool clearResults = false}) {
    _debounceTimer?.cancel();
    _debounceTimer = null;
    _suggestionStore.cancel(clearResults: clearResults);
  }

  @override
  void dispose() {
    _cancelPendingSearch();
    focusNode.dispose();
    _filter.dispose();
    _sauceStore.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;
    final l10n = I18n.of(context);
    final numericId = int.tryParse(_filter.text);
    final shortcutItems = <NumericIdShortcutItem>[
      if (idV && numericId != null) ...[
        NumericIdShortcutItem(
          icon: Icons.image_outlined,
          idText: _filter.text,
          label: l10n.illust_id,
          onTap: () {
            Navigator.of(context).push(MaterialPageRoute(
                builder: (context) => IllustLightingPage(
                      id: numericId,
                    )));
          },
        ),
        NumericIdShortcutItem(
          icon: Icons.person_outline,
          idText: _filter.text,
          label: l10n.painter_id,
          onTap: () {
            Navigator.of(context).push(MaterialPageRoute(
                builder: (context) => UsersPage(
                      id: numericId,
                    )));
          },
        ),
        if (_filter.text.length < 5)
          NumericIdShortcutItem(
            icon: Icons.auto_stories_outlined,
            idText: _filter.text,
            label: l10n.pixivision_id,
            onTap: () {
              Navigator.of(context).push(MaterialPageRoute(
                  builder: (context) => SoupPage(
                        url:
                            "https://www.pixivision.net/zh/a/${_filter.text.trim()}",
                        spotlight: null,
                      )));
            },
          ),
      ],
    ];

    return Scaffold(
      appBar: _buildAppBar(context),
      floatingActionButton: PixEzFab(
        semanticLabel: l10n.search_by_image,
        onPressed: () async {
          _sauceStore.findImage(context: context);
        },
        child: const Icon(Icons.add_photo_alternate),
      ),
      body: Column(
        children: [
          Container(
            height: 1,
            color: colorScheme.outlineVariant,
          ),
          Expanded(
            child: CustomScrollView(
              slivers: [
                SliverToBoxAdapter(
                  child: Padding(
                    padding: const EdgeInsets.all(8.0),
                    child: Wrap(
                      spacing: 10,
                      children: [
                        for (String i in tagGroup)
                          ActionChip(
                              label: Text(i),
                              onPressed: () {
                                final start = _filter.text.indexOf(i);
                                if (start != -1)
                                  _filter.selection =
                                      TextSelection.fromPosition(TextPosition(
                                          offset: start + i.length));
                              })
                      ],
                    ),
                  ),
                ),
                if (shortcutItems.isNotEmpty)
                  SliverNumericIdShortcuts(items: shortcutItems),
                Observer(
                  builder: (context) {
                    final tags = _suggestionStore.autoWords?.tags;
                    if (tags == null || tags.isEmpty) {
                      return const SliverToBoxAdapter(child: SizedBox.shrink());
                    }
                    return SliverList(
                      delegate: SliverChildBuilderDelegate((context, index) {
                        return GestureDetector(
                          onLongPress: () {
                            HapticUtil.heavy();
                            Clipboard.setData(
                                ClipboardData(text: tags[index].name));
                            Toaster.showText(
                                I18n.of(context).copied_to_clipboard);
                          },
                          child: ListTile(
                            onTap: () {
                              _cancelPendingSearch();
                              if (tagGroup.length > 1) {
                                tagGroup.last = tags[index].name;
                                var text = tagGroup.join(" ");
                                _filter.text = text;
                                _filter.selection = TextSelection.fromPosition(
                                    TextPosition(offset: text.length));
                                setState(() {});
                              } else {
                                FocusScope.of(context).unfocus();
                                Navigator.of(context, rootNavigator: true)
                                    .push(MaterialPageRoute(builder: (context) {
                                  return ResultPage(
                                    word: tags[index].name,
                                    translatedName:
                                        tags[index].translated_name ?? "",
                                  );
                                }));
                              }
                            },
                            title: Text(tags[index].name),
                            subtitle: Text(tags[index].translated_name ?? ""),
                          ),
                        );
                      }, childCount: tags.length),
                    );
                  },
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  AppBar _buildAppBar(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;
    final l10n = I18n.of(context);
    return AppBar(
      backgroundColor: colorScheme.surfaceContainerHigh,
      foregroundColor: colorScheme.onSurface,
      scrolledUnderElevation: 0,
      iconTheme: IconThemeData(color: colorScheme.onSurface),
      title: _textField(context, TextInputType.text, focusNode),
      actions: <Widget>[
        if (_filter.text.isNotEmpty)
          PixEzIconButton(
            semanticLabel: l10n.clear,
            icon: Icon(Icons.close, color: colorScheme.onSurface),
            onPressed: () {
              _filter.clear();
              onChange('');
            },
          ),
        PixEzIconButton(
          semanticLabel: l10n.paste,
          icon: Icon(Icons.paste, color: colorScheme.onSurface),
          onPressed: () async {
            try {
              final data = await Clipboard.getData('text/plain');
              if (data != null && data.text != null && data.text!.isNotEmpty) {
                _filter.text = data.text!;
                onChange(data.text!);
              }
            } catch (e) {}
          },
        ),
      ],
    );
  }

  Future<void> onChange(String query) async {
    final tags = query
        .split(" ")
        .map((e) => e.trim())
        .takeWhile((value) => value.isNotEmpty)
        .toList();
    final isNum = int.tryParse(query) != null;
    setState(() {
      tagGroup.clear();
      if (tags.length > 1) tagGroup.addAll(tags);
      idV = isNum;
    });
    if (query.startsWith('https://')) {
      _cancelPendingSearch(clearResults: true);
      Leader.pushWithUri(context, Uri.parse(query));
      _filter.clear();
      return;
    }
    final word = query.trim();
    if (word.isEmpty) {
      _cancelPendingSearch(clearResults: true);
      return;
    }
    if (isNum && word.length > 5) {
      _cancelPendingSearch();
      return; //超过五个数字应该就不需要给建议了吧
    }
    if (tags.isEmpty || tags.last.isEmpty) {
      _cancelPendingSearch();
      return;
    }
    final targetWord = tags.last;
    _debounceTimer?.cancel();
    _debounceTimer = Timer(SearchSuggestionPage.searchDebounceDuration, () {
      _debounceTimer = null;
      if (!mounted) return;
      _suggestionStore.fetch(targetWord);
    });
  }

  Widget _textField(
      BuildContext context, TextInputType inputType, FocusNode node) {
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;
    return PixezTextFormField(
      controller: _filter,
      focusNode: node,
      labelText: I18n.of(context).search,
      compact: true,
      keyboardType: inputType,
      autofocus: true,
      cursorColor: colorScheme.primary,
      style: theme.textTheme.bodyLarge?.copyWith(
        color: colorScheme.onSurface,
      ),
      border: InputBorder.none,
      hintText: I18n.of(context).search_word_or_paste_link,
      hintStyle: theme.textTheme.bodyLarge?.copyWith(
        color: colorScheme.onSurfaceVariant,
      ),
      onTap: () {
        FocusScope.of(context).requestFocus(node);
      },
      onChanged: (query) {
        onChange(query);
      },
      onFieldSubmitted: (s) {
        _cancelPendingSearch();
        var word = s.trim();
        if (word.isEmpty) return;
        Navigator.of(context, rootNavigator: true).push(MaterialPageRoute(
            builder: (context) => ResultPage(
                  word: word,
                )));
      },
    );
  }
}
