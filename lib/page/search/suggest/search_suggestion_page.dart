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
import 'package:pixez/component/md3_common.dart';
import 'package:pixez/er/leader.dart';
import 'package:pixez/i18n.dart';
import 'package:pixez/main.dart';
import 'package:pixez/models/tags.dart';
import 'package:pixez/page/novel/search/novel_result_page.dart';
import 'package:pixez/page/novel/series/novel_series_page.dart';
import 'package:pixez/page/novel/user/novel_users_page.dart';
import 'package:pixez/page/novel/viewer/novel_viewer.dart';
import 'package:pixez/page/picture/illust_lighting_page.dart';
import 'package:pixez/page/saucenao/sauce_store.dart';
import 'package:pixez/page/search/result_page.dart';
import 'package:pixez/page/search/suggest/suggestion_store.dart';
import 'package:pixez/page/soup/soup_page.dart';
import 'package:pixez/page/user/users_page.dart';
import 'package:pixez/theme/app_feedback.dart';
import 'package:pixez/theme/app_tokens.dart';
import 'package:pixez/theme/foldable_layout.dart';
import 'package:pixez/utils/haptic_util.dart';

class SearchSuggestionPage extends StatefulWidget {
  final String? preword;
  final bool isNovel;
  final Object? searchBarHeroTag;

  const SearchSuggestionPage({
    Key? key,
    this.preword,
    this.isNovel = false,
    this.searchBarHeroTag,
  }) : super(key: key);

  @override
  _SearchSuggestionPageState createState() => _SearchSuggestionPageState();
}

class _SearchSuggestionPageState extends State<SearchSuggestionPage> {
  late TextEditingController _filter;
  late SuggestionStore _suggestionStore;
  late SauceStore _sauceStore;
  FocusNode focusNode = FocusNode();
  final List<String> tagGroup = <String>[];
  bool idV = false;

  @override
  void initState() {
    final initial = widget.preword ?? '';
    idV = initial.trim().isNotEmpty && int.tryParse(initial.trim()) != null;
    _suggestionStore = SuggestionStore();
    _sauceStore = SauceStore();
    _sauceStore.observableStream.listen((event) {
      if (event != null && _sauceStore.results.isNotEmpty) {
        if (!mounted) return;
        Leader.push(
          context,
          PageView(
            children: _sauceStore.results
                .map((element) => IllustLightingPage(id: element))
                .toList(),
          ),
        );
      } else {
        AppFeedback.showMessage(I18n.ofContext().no_result);
      }
    });
    _filter = TextEditingController(text: initial);
    final tags = initial
        .split(' ')
        .map((e) => e.trim())
        .where((value) => value.isNotEmpty)
        .toList();
    if (tags.length > 1) tagGroup.addAll(tags);
    super.initState();
    tagHistoryStore.fetch();
    if (initial.trim().isNotEmpty && !idV) {
      _suggestionStore.fetch(tags.isNotEmpty ? tags.last : initial.trim());
    }
  }

  @override
  void dispose() {
    focusNode.dispose();
    _filter.dispose();
    _sauceStore.dispose();
    super.dispose();
  }

  void _openTagResult(String word, {String translatedName = ''}) {
    final trimmed = word.trim();
    if (trimmed.isEmpty) return;
    FocusScope.of(context).unfocus();
    if (widget.isNovel) {
      Leader.push(
        context,
        NovelResultPage(
          word: trimmed,
          translatedName: translatedName.isEmpty ? null : translatedName,
        ),
        rootNavigator: true,
      );
    } else {
      Leader.push(
        context,
        ResultPage(word: trimmed, translatedName: translatedName),
        rootNavigator: true,
      );
    }
  }

  Widget _buildIdSuggestions(BuildContext context, int parsedId) {
    final l10n = I18n.of(context);
    final tokens = AppTokens.of(context);
    final colorScheme = Theme.of(context).colorScheme;

    final tiles = <Widget>[
      if (widget.isNovel) ...[
        ListTile(
          leading: Icon(Icons.menu_book_outlined, color: colorScheme.primary),
          title: Text('$parsedId'),
          subtitle: Text(l10n.novel_search_novel_id),
          trailing: const Icon(Icons.chevron_right, size: 20),
          onTap: () {
            HapticUtil.selectionClick();
            Leader.push(context, NovelViewerPage(id: parsedId));
          },
        ),
        ListTile(
          leading: Icon(
            Icons.auto_stories_outlined,
            color: colorScheme.primary,
          ),
          title: Text('$parsedId'),
          subtitle: Text(l10n.novel_search_series_id),
          trailing: const Icon(Icons.chevron_right, size: 20),
          onTap: () {
            HapticUtil.selectionClick();
            Leader.push(context, NovelSeriesPage(parsedId));
          },
        ),
        ListTile(
          leading: Icon(Icons.person_outline, color: colorScheme.primary),
          title: Text('$parsedId'),
          subtitle: Text(l10n.novel_search_author_id),
          trailing: const Icon(Icons.chevron_right, size: 20),
          onTap: () {
            HapticUtil.selectionClick();
            Leader.push(context, NovelUsersPage(id: parsedId));
          },
        ),
      ] else ...[
        ListTile(
          leading: Icon(Icons.image_outlined, color: colorScheme.primary),
          title: Text('$parsedId'),
          subtitle: Text(l10n.illust_id),
          trailing: const Icon(Icons.chevron_right, size: 20),
          onTap: () {
            HapticUtil.selectionClick();
            Leader.push(context, IllustLightingPage(id: parsedId));
          },
        ),
        ListTile(
          leading: Icon(Icons.person_outline, color: colorScheme.primary),
          title: Text('$parsedId'),
          subtitle: Text(l10n.painter_id),
          trailing: const Icon(Icons.chevron_right, size: 20),
          onTap: () {
            HapticUtil.selectionClick();
            Leader.push(context, UsersPage(id: parsedId));
          },
        ),
        ListTile(
          leading: Icon(Icons.menu_book_outlined, color: colorScheme.primary),
          title: Text('$parsedId'),
          subtitle: Text(l10n.novel_search_novel_id),
          trailing: const Icon(Icons.chevron_right, size: 20),
          onTap: () {
            HapticUtil.selectionClick();
            Leader.push(context, NovelViewerPage(id: parsedId));
          },
        ),
        if (_filter.text.trim().length < 5)
          ListTile(
            leading: Icon(Icons.article_outlined, color: colorScheme.primary),
            title: Text('$parsedId'),
            subtitle: const Text('Pixivision Id'),
            trailing: const Icon(Icons.chevron_right, size: 20),
            onTap: () {
              HapticUtil.selectionClick();
              Leader.push(
                context,
                SoupPage(
                  url: 'https://www.pixivision.net/zh/a/$parsedId',
                  spotlight: null,
                ),
              );
            },
          ),
      ],
    ];

    return Padding(
      padding: EdgeInsets.fromLTRB(
        tokens.spacingLg,
        tokens.spacingMd,
        tokens.spacingLg,
        tokens.spacingSm,
      ),
      child: Card(
        elevation: 0,
        margin: EdgeInsets.zero,
        color: colorScheme.surfaceContainerLow,
        clipBehavior: Clip.antiAlias,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(tokens.radiusMd),
          side: userSetting.isEInkMode
              ? BorderSide(color: colorScheme.outline)
              : BorderSide.none,
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            for (var i = 0; i < tiles.length; i++) ...[
              if (i > 0) Divider(height: 1, color: colorScheme.outlineVariant),
              tiles[i],
            ],
          ],
        ),
      ),
    );
  }

  Widget _buildRecentHistorySection(
    BuildContext context,
    List<TagsPersist> historyTags,
  ) {
    final tokens = AppTokens.of(context);
    final colorScheme = Theme.of(context).colorScheme;
    final l10n = I18n.of(context);
    final isEInk = userSetting.isEInkMode;
    final recent = historyTags.take(16).toList(growable: false);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        AppSectionHeader(title: l10n.history),
        Padding(
          padding: EdgeInsets.symmetric(horizontal: tokens.spacingLg),
          child: Wrap(
            spacing: tokens.spacingSm,
            runSpacing: tokens.spacingXs,
            children: [
              for (final tag in recent)
                InputChip(
                  avatar: Icon(
                    Icons.history_rounded,
                    size: 16,
                    color: colorScheme.onSurfaceVariant,
                  ),
                  label: Text(tag.name),
                  visualDensity: VisualDensity.compact,
                  backgroundColor: colorScheme.surfaceContainerLow,
                  shape: const StadiumBorder(),
                  side: BorderSide(
                    color: isEInk
                        ? colorScheme.outline
                        : colorScheme.outlineVariant.withValues(alpha: 0.55),
                  ),
                  onPressed: () {
                    HapticUtil.selectionClick();
                    _openTagResult(
                      tag.name,
                      translatedName: tag.translatedName,
                    );
                  },
                  onDeleted: tag.id != null
                      ? () {
                          HapticUtil.light();
                          tagHistoryStore.delete(tag.id!);
                        }
                      : null,
                ),
            ],
          ),
        ),
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;
    final tokens = AppTokens.of(context);

    return Observer(
      builder: (context) {
        final queryTrimmed = _filter.text.trim();
        final parsedId = idV ? int.tryParse(queryTrimmed) : null;
        final historyTags = tagHistoryStore.tags
            .where(
              (element) => widget.isNovel
                  ? element.type == 1
                  : (element.type == null || element.type == 0),
            )
            .toList(growable: false);

        return Scaffold(
          appBar: _buildAppBar(context),
          floatingActionButton: widget.isNovel
              ? null
              : FloatingActionButton(
                  onPressed: () async {
                    _sauceStore.findImage(context: context);
                  },
                  child: const Icon(Icons.add_photo_alternate_outlined),
                ),
          body: Column(
            children: [
              Divider(
                height: 1,
                thickness: 1,
                color: colorScheme.outlineVariant,
              ),
              Expanded(
                child: AppReadableContainer(
                  maxWidth: 720,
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
                                for (final String i in tagGroup)
                                  ActionChip(
                                    label: Text(i),
                                    visualDensity: VisualDensity.compact,
                                    shape: const StadiumBorder(),
                                    onPressed: () {
                                      final start = _filter.text.indexOf(i);
                                      if (start != -1) {
                                        _filter.selection =
                                            TextSelection.fromPosition(
                                              TextPosition(
                                                offset: start + i.length,
                                              ),
                                            );
                                      }
                                    },
                                  ),
                              ],
                            ),
                          ),
                        ),
                      if (parsedId != null)
                        SliverToBoxAdapter(
                          child: _buildIdSuggestions(context, parsedId),
                        ),
                      if (queryTrimmed.isEmpty && historyTags.isNotEmpty)
                        SliverToBoxAdapter(
                          child: _buildRecentHistorySection(
                            context,
                            historyTags,
                          ),
                        ),
                      if (_suggestionStore.autoWords != null &&
                          _suggestionStore.autoWords!.tags.isNotEmpty)
                        SliverList(
                          delegate: SliverChildBuilderDelegate((
                            context,
                            index,
                          ) {
                            final tags = _suggestionStore.autoWords!.tags;
                            final tag = tags[index];
                            return ListTile(
                              leading: Icon(
                                Icons.tag_rounded,
                                size: 20,
                                color: colorScheme.primary,
                              ),
                              trailing: IconButton(
                                visualDensity: VisualDensity.compact,
                                icon: Icon(
                                  Icons.north_west_rounded,
                                  size: 18,
                                  color: colorScheme.onSurfaceVariant,
                                ),
                                onPressed: () {
                                  HapticUtil.selectionClick();
                                  final nextText = tagGroup.length > 1
                                      ? ([
                                          ...tagGroup.sublist(
                                            0,
                                            tagGroup.length - 1,
                                          ),
                                          tag.name,
                                        ].join(' '))
                                      : '${tag.name} ';
                                  _filter.text = nextText;
                                  _filter.selection =
                                      TextSelection.fromPosition(
                                        TextPosition(offset: nextText.length),
                                      );
                                  onChange(nextText);
                                },
                              ),
                              onLongPress: () {
                                HapticUtil.heavy();
                                Clipboard.setData(
                                  ClipboardData(text: tag.name),
                                );
                                AppFeedback.showMessage(
                                  I18n.of(context).copied_to_clipboard,
                                  context: context,
                                );
                              },
                              onTap: () {
                                HapticUtil.selectionClick();
                                if (tagGroup.length > 1) {
                                  tagGroup[tagGroup.length - 1] = tag.name;
                                  final text = tagGroup.join(' ');
                                  _filter.text = text;
                                  _filter.selection =
                                      TextSelection.fromPosition(
                                        TextPosition(offset: text.length),
                                      );
                                  setState(() {});
                                } else {
                                  _openTagResult(
                                    tag.name,
                                    translatedName: tag.translated_name ?? '',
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
                      SliverToBoxAdapter(
                        child: SizedBox(
                          height: MediaQuery.paddingOf(context).bottom + 72,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ],
          ),
        );
      },
    );
  }

  PreferredSizeWidget _buildAppBar(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;
    return AppBar(
      backgroundColor: colorScheme.surfaceContainerHigh,
      elevation: 0,
      scrolledUnderElevation: 0,
      surfaceTintColor: Colors.transparent,
      automaticallyImplyLeading: false,
      leading: IconButton(
        icon: Icon(Icons.arrow_back, color: colorScheme.onSurface),
        tooltip: MaterialLocalizations.of(context).backButtonTooltip,
        onPressed: () => Navigator.of(context).maybePop(),
      ),
      titleSpacing: 4,
      title: Padding(
        padding: const EdgeInsetsDirectional.only(end: 4),
        child: _textField(context, TextInputType.text, focusNode),
      ),
      actions: <Widget>[
        ValueListenableBuilder<TextEditingValue>(
          valueListenable: _filter,
          builder: (context, val, _) {
            if (val.text.isEmpty) return const SizedBox.shrink();
            return IconButton(
              icon: const Icon(Icons.close),
              onPressed: () {
                HapticUtil.light();
                _filter.clear();
                tagGroup.clear();
                _suggestionStore.autoWords = null;
                setState(() {
                  idV = false;
                });
              },
            );
          },
        ),
        IconButton(
          icon: const Icon(Icons.content_paste_outlined),
          onPressed: () async {
            try {
              final data = await Clipboard.getData('text/plain');
              if (data != null &&
                  data.text != null &&
                  data.text!.isNotEmpty) {
                HapticUtil.selectionClick();
                _filter.text = data.text!;
                _filter.selection = TextSelection.fromPosition(
                  TextPosition(offset: data.text!.length),
                );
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
    final tags = query
        .split(' ')
        .map((e) => e.trim())
        .where((value) => value.isNotEmpty)
        .toList();
    if (tags.length > 1) tagGroup.addAll(tags);
    final trimmed = query.trim();
    final bool isNum = int.tryParse(trimmed) != null;
    setState(() {
      idV = isNum;
    });
    if (trimmed.startsWith('https://')) {
      Leader.pushWithUri(context, Uri.parse(trimmed));
      _filter.clear();
      return;
    }
    if (trimmed.isEmpty) return;
    if (isNum && trimmed.length > 5) return;
    final word = tags.isNotEmpty ? tags.last : trimmed;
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
      onChanged: onChange,
      onSubmitted: (s) => _openTagResult(s),
      decoration: InputDecoration(
        filled: false,
        border: InputBorder.none,
        enabledBorder: InputBorder.none,
        focusedBorder: InputBorder.none,
        contentPadding: const EdgeInsets.symmetric(
          horizontal: 8,
          vertical: 12,
        ),
        hintText: I18n.of(context).search_word_or_paste_link,
        hintStyle: Theme.of(context).textTheme.bodyLarge?.copyWith(
          color: colorScheme.onSurfaceVariant,
        ),
      ),
    );
  }
}
