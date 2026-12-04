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

import 'package:flutter/services.dart';
import 'package:flutter_mobx/flutter_mobx.dart';
import 'package:material_ui/material_ui.dart';
import 'package:pixez/er/leader.dart';
import 'package:pixez/i18n.dart';
import 'package:pixez/page/picture/illust_lighting_page.dart';
import 'package:pixez/page/saucenao/sauce_store.dart';
import 'package:pixez/page/search/result_page.dart';
import 'package:pixez/page/search/suggest/suggestion_store.dart';
import 'package:pixez/page/soup/soup_page.dart';
import 'package:pixez/page/user/users_page.dart';
import 'package:pixez/theme/app_feedback.dart';
import 'package:pixez/theme/app_tokens.dart';
import 'package:pixez/utils/haptic_util.dart';

class SearchSuggestionPage extends StatefulWidget {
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

  @override
  void initState() {
    idV = widget.preword != null && int.tryParse(widget.preword!) != null;
    _suggestionStore = SuggestionStore();
    _sauceStore = SauceStore();
    _sauceStore.observableStream.listen((event) {
      if (event != null && _sauceStore.results.isNotEmpty) {
        if (!mounted) return;
        Navigator.of(context).push(
          MaterialPageRoute(
            builder: (context) => PageView(
              children: _sauceStore.results
                  .map((element) => IllustLightingPage(id: element))
                  .toList(),
            ),
          ),
        );
      } else {
        AppFeedback.showMessage(I18n.ofContext().no_result);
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

  @override
  void dispose() {
    focusNode.dispose();
    _filter.dispose();
    _sauceStore.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;
    final tokens = AppTokens.of(context);

    return Observer(builder: (context) {
      return Scaffold(
        appBar: _buildAppBar(context),
        floatingActionButton: FloatingActionButton(
          onPressed: () async {
            _sauceStore.findImage(context: context);
          },
          child: const Icon(Icons.add_photo_alternate_outlined),
        ),
        body: Column(
          children: [
            Divider(height: 1, thickness: 1, color: colorScheme.outlineVariant),
            Expanded(
              child: CustomScrollView(
                slivers: [
                  if (tagGroup.isNotEmpty)
                    SliverToBoxAdapter(
                      child: Padding(
                        padding: EdgeInsets.symmetric(
                          horizontal: tokens.spacingLg,
                          vertical: tokens.spacingSm,
                        ),
                        child: Wrap(
                          spacing: tokens.spacingSm,
                          runSpacing: tokens.spacingXs,
                          children: [
                            for (String i in tagGroup)
                              ActionChip(
                                label: Text(i),
                                visualDensity: VisualDensity.compact,
                                onPressed: () {
                                  final start = _filter.text.indexOf(i);
                                  if (start != -1) {
                                    _filter.selection =
                                        TextSelection.fromPosition(
                                      TextPosition(offset: start + i.length),
                                    );
                                  }
                                },
                              ),
                          ],
                        ),
                      ),
                    ),
                  SliverVisibility(
                    visible: idV,
                    sliver: SliverList(
                      delegate: SliverChildBuilderDelegate((context, index) {
                        if (index == 0) {
                          return ListTile(
                            leading: const Icon(Icons.image_outlined),
                            title: Text(_filter.text),
                            subtitle: Text(I18n.of(context).illust_id),
                            onTap: () {
                              Navigator.of(context).push(
                                MaterialPageRoute(
                                  builder: (context) => IllustLightingPage(
                                    id: int.tryParse(_filter.text)!,
                                  ),
                                ),
                              );
                            },
                          );
                        }
                        if (index == 1) {
                          return ListTile(
                            leading: const Icon(Icons.person_outline),
                            title: Text(_filter.text),
                            subtitle: Text(I18n.of(context).painter_id),
                            onTap: () {
                              Navigator.of(context).push(
                                MaterialPageRoute(
                                  builder: (context) => UsersPage(
                                    id: int.tryParse(_filter.text)!,
                                  ),
                                ),
                              );
                            },
                          );
                        }
                        if (index == 2 && _filter.text.length < 5) {
                          return ListTile(
                            leading: const Icon(Icons.article_outlined),
                            title: Text(_filter.text),
                            subtitle: const Text("Pixivision Id"),
                            onTap: () {
                              Navigator.of(context).push(
                                MaterialPageRoute(
                                  builder: (context) => SoupPage(
                                    url:
                                        "https://www.pixivision.net/zh/a/${_filter.text.trim()}",
                                    spotlight: null,
                                  ),
                                ),
                              );
                            },
                          );
                        }
                        return const SizedBox.shrink();
                      }, childCount: 3),
                    ),
                  ),
                  if (_suggestionStore.autoWords != null &&
                      _suggestionStore.autoWords!.tags.isNotEmpty)
                    SliverList(
                      delegate: SliverChildBuilderDelegate((context, index) {
                        final tags = _suggestionStore.autoWords!.tags;
                        final tag = tags[index];
                        return ListTile(
                          leading: const Icon(Icons.tag, size: 20),
                          onLongPress: () {
                            HapticUtil.heavy();
                            Clipboard.setData(ClipboardData(text: tag.name));
                            AppFeedback.showMessage(
                              I18n.of(context).copied_to_clipboard,
                              context: context,
                            );
                          },
                          onTap: () {
                            if (tagGroup.length > 1) {
                              tagGroup.last = tag.name;
                              var text = tagGroup.join(" ");
                              _filter.text = text;
                              _filter.selection = TextSelection.fromPosition(
                                TextPosition(offset: text.length),
                              );
                              setState(() {});
                            } else {
                              FocusScope.of(context).unfocus();
                              Navigator.of(context, rootNavigator: true).push(
                                MaterialPageRoute(
                                  builder: (context) {
                                    return ResultPage(
                                      word: tag.name,
                                      translatedName: tag.translated_name ?? "",
                                    );
                                  },
                                ),
                              );
                            }
                          },
                          title: Text(tag.name),
                          subtitle: (tag.translated_name ?? '').isNotEmpty
                              ? Text(tag.translated_name!)
                              : null,
                        );
                      }, childCount: _suggestionStore.autoWords!.tags.length),
                    ),
                ],
              ),
            ),
          ],
        ),
      );
    });
  }

  AppBar _buildAppBar(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;
    return AppBar(
      backgroundColor: colorScheme.surfaceContainerHigh,
      surfaceTintColor: Colors.transparent,
      titleSpacing: 0,
      title: _textField(context, TextInputType.text, focusNode),
      actions: <Widget>[
        if (_filter.text.isNotEmpty)
          IconButton(
            icon: const Icon(Icons.close),
            onPressed: () {
              _filter.clear();
              tagGroup.clear();
              setState(() {
                idV = false;
              });
            },
          ),
        IconButton(
          icon: const Icon(Icons.content_paste_outlined),
          onPressed: () async {
            try {
              final data = await Clipboard.getData('text/plain');
              if (data != null && data.text != null && data.text!.isNotEmpty) {
                _filter.text = data.text!;
                onChange(data.text!);
              }
            } catch (_) {}
          },
        ),
      ],
    );
  }

  Future<void> onChange(String query) async {
    tagGroup.clear();
    var tags = query
        .split(" ")
        .map((e) => e.trim())
        .takeWhile((value) => value.isNotEmpty);
    if (tags.length > 1) tagGroup.addAll(tags);
    bool isNum = int.tryParse(query) != null;
    setState(() {
      idV = isNum;
    });
    if (query.startsWith('https://')) {
      Leader.pushWithUri(context, Uri.parse(query));
      _filter.clear();
      return;
    }
    var word = query.trim();
    if (word.isEmpty) return;
    if (isNum && word.length > 5) return; //超过五个数字应该就不需要给建议了吧
    word = tags.last;
    if (word.isEmpty) return;
    _suggestionStore.fetch(word);
  }

  TextField _textField(
    BuildContext context,
    TextInputType inputType,
    FocusNode node,
  ) {
    final colorScheme = Theme.of(context).colorScheme;
    return TextField(
      controller: _filter,
      focusNode: node,
      keyboardType: inputType,
      textInputAction: TextInputAction.search,
      autofocus: true,
      style: Theme.of(context).textTheme.bodyLarge?.copyWith(
        color: colorScheme.onSurface,
      ),
      onTap: () {
        FocusScope.of(context).requestFocus(node);
      },
      onChanged: (query) {
        onChange(query);
      },
      onSubmitted: (s) {
        var word = s.trim();
        if (word.isEmpty) return;
        Navigator.of(context, rootNavigator: true).push(
          MaterialPageRoute(
            builder: (context) => ResultPage(word: word),
          ),
        );
      },
      decoration: InputDecoration(
        filled: false,
        border: InputBorder.none,
        enabledBorder: InputBorder.none,
        focusedBorder: InputBorder.none,
        contentPadding: const EdgeInsets.symmetric(vertical: 12),
        hintText: I18n.of(context).search_word_or_paste_link,
        hintStyle: Theme.of(context).textTheme.bodyLarge?.copyWith(
          color: colorScheme.onSurfaceVariant,
        ),
      ),
    );
  }
}
