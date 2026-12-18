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
 */

import 'package:dio/dio.dart';
import 'package:flutter_mobx/flutter_mobx.dart';
import 'package:material_ui/material_ui.dart';
import 'package:pixez/component/md3_common.dart';
import 'package:pixez/component/pixiv_image.dart';
import 'package:pixez/er/leader.dart';
import 'package:pixez/er/lprinter.dart';
import 'package:pixez/i18n.dart';
import 'package:pixez/main.dart';
import 'package:pixez/models/tags.dart';
import 'package:pixez/models/trend_tags.dart';
import 'package:pixez/network/api_client.dart';
import 'package:pixez/page/hello/main_shell.dart';
import 'package:pixez/page/novel/component/novel_card.dart';
import 'package:pixez/page/novel/search/novel_result_page.dart';
import 'package:pixez/page/novel/series/novel_series_page.dart';
import 'package:pixez/page/novel/user/novel_users_page.dart';
import 'package:pixez/page/novel/viewer/novel_viewer.dart';
import 'package:pixez/page/picture/illust_lighting_page.dart';
import 'package:pixez/theme/app_tokens.dart';
import 'package:pixez/theme/foldable_layout.dart';

class NovelSearchPage extends StatefulWidget {
  final String? initialQuery;

  const NovelSearchPage({super.key, this.initialQuery});

  @override
  State<NovelSearchPage> createState() => _NovelSearchPageState();
}

class _NovelSearchPageState extends State<NovelSearchPage> {
  late TextEditingController _textEditingController;
  List<TrendTags> _tags = [];
  int? _id;
  bool _isLoading = false;
  String? _errorMessage;

  @override
  void initState() {
    tagHistoryStore.fetch();
    final initial = widget.initialQuery ?? '';
    _textEditingController = TextEditingController(text: initial);
    _id = int.tryParse(initial.trim());
    super.initState();
    fetch();
  }

  Future<void> fetch() async {
    if (mounted) {
      setState(() {
        _isLoading = true;
        _errorMessage = null;
      });
    } else {
      _isLoading = true;
      _errorMessage = null;
    }
    try {
      Response response = await apiClient.getNovelTrendTags();
      TrendingTag trendingTag = TrendingTag.fromJson(response.data);
      if (!mounted) return;
      setState(() {
        _tags = trendingTag.trend_tags;
        _isLoading = false;
      });
    } catch (e) {
      LPrinter.d(e);
      if (!mounted) return;
      setState(() {
        _errorMessage = e.toString();
        _isLoading = false;
      });
    }
  }

  @override
  void dispose() {
    _textEditingController.dispose();
    super.dispose();
  }

  void _submitSearch(String raw) {
    final value = raw.trim();
    if (value.isEmpty) return;
    Leader.push(
      context,
      NovelResultPage(word: value),
      icon: const Icon(Icons.search),
      title: Text(value),
    );
  }

  Future<void> _confirmClearHistory(BuildContext context) async {
    final l10n = I18n.of(context);
    final confirmed = await showDialog<bool>(
      context: context,
      anchorPoint: AppFoldableSpec.of(context).dialogAnchorPoint,
      builder: (dialogContext) {
        return AlertDialog(
          title: Text(l10n.clear_search_tag_history),
          actions: [
            TextButton(
              onPressed: () => Navigator.of(dialogContext).pop(false),
              child: Text(l10n.cancel),
            ),
            FilledButton.tonal(
              onPressed: () => Navigator.of(dialogContext).pop(true),
              child: Text(l10n.ok),
            ),
          ],
        );
      },
    );
    if (confirmed == true) {
      tagHistoryStore.deleteAll();
    }
  }

  Future<void> _confirmDeleteTag(BuildContext context, TagsPersist tag) async {
    final l10n = I18n.of(context);
    final confirmed = await showDialog<bool>(
      context: context,
      anchorPoint: AppFoldableSpec.of(context).dialogAnchorPoint,
      builder: (dialogContext) {
        return AlertDialog(
          title: Text('${l10n.delete}?'),
          content: Text(tag.name),
          actions: [
            TextButton(
              onPressed: () => Navigator.of(dialogContext).pop(false),
              child: Text(l10n.cancel),
            ),
            FilledButton.tonal(
              onPressed: () => Navigator.of(dialogContext).pop(true),
              child: Text(l10n.ok),
            ),
          ],
        );
      },
    );
    if (confirmed == true && tag.id != null) {
      tagHistoryStore.delete(tag.id!);
    }
  }

  Widget _buildSearchInput(BuildContext context) {
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;
    final tokens = AppTokens.of(context);
    final l10n = I18n.of(context);

    return Container(
      height: 52,
      decoration: BoxDecoration(
        color: colorScheme.surfaceContainerHigh,
        borderRadius: BorderRadius.circular(tokens.radiusFull),
      ),
      alignment: Alignment.center,
      child: TextField(
        controller: _textEditingController,
        textInputAction: TextInputAction.search,
        style: theme.textTheme.bodyLarge?.copyWith(color: colorScheme.onSurface),
        decoration: InputDecoration(
          hintText: l10n.search_word_or_paste_link,
          hintStyle: theme.textTheme.bodyLarge?.copyWith(
            color: colorScheme.onSurfaceVariant,
          ),
          filled: false,
          border: InputBorder.none,
          enabledBorder: InputBorder.none,
          focusedBorder: InputBorder.none,
          contentPadding: const EdgeInsets.symmetric(vertical: 14),
          prefixIcon: Icon(
            Icons.search,
            size: 24,
            color: colorScheme.onSurfaceVariant,
          ),
          suffixIcon: ValueListenableBuilder<TextEditingValue>(
            valueListenable: _textEditingController,
            builder: (context, value, _) {
              return Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  if (value.text.isNotEmpty)
                    IconButton(
                      visualDensity: VisualDensity.compact,
                      icon: const Icon(Icons.close, size: 18),
                      onPressed: () {
                        _textEditingController.clear();
                        setState(() {
                          _id = null;
                        });
                      },
                    ),
                  IconButton(
                    visualDensity: VisualDensity.compact,
                    icon: const Icon(Icons.arrow_forward, size: 18),
                    onPressed: () => _submitSearch(_textEditingController.text),
                  ),
                ],
              );
            },
          ),
        ),
        onChanged: (v) {
          final parsed = int.tryParse(v.trim());
          if (parsed != _id) {
            setState(() {
              _id = parsed;
            });
          }
        },
        onSubmitted: _submitSearch,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;
    final tokens = AppTokens.of(context);
    final l10n = I18n.of(context);
    final safePadding = MediaQuery.maybePaddingOf(context) ?? EdgeInsets.zero;
    final canPop = Navigator.maybeOf(context)?.canPop() ?? false;
    final showSwitcher =
        !canPop &&
        widget.initialQuery == null &&
        shouldShowNovelInlineModeSwitcher(context);

    return Scaffold(
      body: Observer(
        builder: (context) {
          final novelHistoryTags = tagHistoryStore.tags
              .where((element) => element.type == 1)
              .toList(growable: false);

          return RefreshIndicator(
            onRefresh: fetch,
            child: CustomScrollView(
              physics: const AlwaysScrollableScrollPhysics(),
              slivers: [
              if (showSwitcher)
                SliverAppBar(
                  pinned: true,
                  automaticallyImplyLeading: false,
                  title: Text(
                    l10n.search,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                  actions: [
                    Padding(
                      padding: EdgeInsetsDirectional.only(
                        end: tokens.spacingMd,
                      ),
                      child: const ContentModeSwitcher(),
                    ),
                  ],
                  bottom: PreferredSize(
                    preferredSize: const Size.fromHeight(60),
                    child: SafeArea(
                      top: false,
                      bottom: false,
                      child: AppReadableContainer(
                        maxWidth: 720,
                        padding: EdgeInsets.fromLTRB(
                          tokens.spacingLg,
                          0,
                          tokens.spacingLg,
                          tokens.spacingMd,
                        ),
                        child: _buildSearchInput(context),
                      ),
                    ),
                  ),
                )
              else
                SliverAppBar(
                  pinned: true,
                  automaticallyImplyLeading: canPop,
                  titleSpacing: canPop ? 0 : tokens.spacingLg,
                  title: Padding(
                    padding: EdgeInsetsDirectional.only(end: tokens.spacingMd),
                    child: ConstrainedBox(
                      constraints: const BoxConstraints(maxWidth: 720),
                      child: _buildSearchInput(context),
                    ),
                  ),
                ),
              if (_id != null)
                SliverToBoxAdapter(
                  child: AppReadableContainer(
                    maxWidth: 720,
                    padding: EdgeInsets.fromLTRB(
                      tokens.spacingMd + safePadding.left,
                      tokens.spacingSm,
                      tokens.spacingMd + safePadding.right,
                      tokens.spacingXs,
                    ),
                    child: Card(
                      elevation: 0,
                      margin: EdgeInsets.zero,
                      color: colorScheme.surfaceContainerLow,
                      clipBehavior: Clip.antiAlias,
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(tokens.radiusMd),
                        side: userSetting.isEInkMode
                            ? BorderSide(
                                color: colorScheme.outlineVariant,
                                width: 1,
                              )
                            : BorderSide.none,
                      ),
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          ListTile(
                            leading: const Icon(Icons.menu_book_outlined),
                            title: Text('$_id'),
                            subtitle: Text(l10n.novel_search_novel_id),
                            trailing: const Icon(Icons.chevron_right),
                            onTap: () {
                              Leader.push(
                                context,
                                NovelViewerPage(id: _id!),
                                icon: const Icon(Icons.menu_book_outlined),
                                title: Text('${l10n.novel}: $_id'),
                              );
                            },
                          ),
                          Divider(
                            height: 1,
                            color: colorScheme.outlineVariant,
                          ),
                          ListTile(
                            leading: const Icon(Icons.auto_stories_outlined),
                            title: Text('$_id'),
                            subtitle: Text(l10n.novel_search_series_id),
                            trailing: const Icon(Icons.chevron_right),
                            onTap: () {
                              Leader.push(
                                context,
                                NovelSeriesPage(_id!),
                                icon: const Icon(Icons.auto_stories_outlined),
                                title: Text('${l10n.novel_search_series_id}: $_id'),
                              );
                            },
                          ),
                          Divider(
                            height: 1,
                            color: colorScheme.outlineVariant,
                          ),
                          ListTile(
                            leading: const Icon(Icons.person_outline),
                            title: Text('$_id'),
                            subtitle: Text(l10n.novel_search_author_id),
                            trailing: const Icon(Icons.chevron_right),
                            onTap: () {
                              Leader.push(
                                context,
                                NovelUsersPage(id: _id!),
                                icon: const Icon(Icons.person_outline),
                                title: Text('${l10n.painter_id}: $_id'),
                              );
                            },
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
              if (novelHistoryTags.isNotEmpty) ...[
                SliverToBoxAdapter(
                  child: SafeArea(
                    top: false,
                    bottom: false,
                    child: AppSectionHeader(
                      title: l10n.search_history,
                      trailing: TextButton.icon(
                        style: TextButton.styleFrom(
                          visualDensity: VisualDensity.compact,
                        ),
                        onPressed: () => _confirmClearHistory(context),
                        icon: const Icon(Icons.delete_outline, size: 16),
                        label: Text(l10n.clear),
                      ),
                    ),
                  ),
                ),
                SliverToBoxAdapter(
                  child: Padding(
                    padding: EdgeInsets.fromLTRB(
                      tokens.spacingLg + safePadding.left,
                      0,
                      tokens.spacingLg + safePadding.right,
                      0,
                    ),
                    child: Wrap(
                      spacing: tokens.spacingSm,
                      runSpacing: tokens.spacingXs,
                      children: [
                        for (final tag in novelHistoryTags)
                          _buildHistoryChip(tag, context),
                      ],
                    ),
                  ),
                ),
              ],
              SliverToBoxAdapter(
                child: SafeArea(
                  top: false,
                  bottom: false,
                  child: AppSectionHeader(title: l10n.recommand_tag),
                ),
              ),
              if (_isLoading && _tags.isEmpty)
                const SliverToBoxAdapter(
                  child: SizedBox(
                    height: 200,
                    child: Center(child: CircularProgressIndicator()),
                  ),
                )
              else if (_errorMessage != null && _tags.isEmpty)
                SliverToBoxAdapter(
                  child: AppErrorState(
                    message: _errorMessage,
                    onRetry: fetch,
                  ),
                )
              else if (_tags.isNotEmpty)
                SliverPadding(
                  padding: EdgeInsets.fromLTRB(
                    tokens.spacingMd + safePadding.left,
                    0,
                    tokens.spacingMd + safePadding.right,
                    tokens.spacingLg + safePadding.bottom,
                  ),
                  sliver: SliverGrid(
                    delegate: SliverChildBuilderDelegate((context, index) {
                      return _buildTagItem(context, _tags[index]);
                    }, childCount: _tags.length),
                    gridDelegate: SliverGridDelegateWithMaxCrossAxisExtent(
                      maxCrossAxisExtent: 180,
                      crossAxisSpacing: tokens.spacingSm,
                      mainAxisSpacing: tokens.spacingSm,
                      childAspectRatio: 1.0,
                    ),
                  ),
                )
              else if (safePadding.bottom > 0)
                SliverToBoxAdapter(
                  child: SizedBox(height: safePadding.bottom),
                ),
            ],
            ),
          );
        },
      ),
    );
  }

  Widget _buildTagItem(BuildContext context, TrendTags tag) {
    final tokens = AppTokens.of(context);
    final colorScheme = Theme.of(context).colorScheme;

    return Card(
      elevation: 0,
      margin: EdgeInsets.zero,
      color: colorScheme.surfaceContainerLow,
      clipBehavior: Clip.antiAlias,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(tokens.radiusMd),
        side: userSetting.isEInkMode
            ? BorderSide(color: colorScheme.outlineVariant, width: 1)
            : BorderSide.none,
      ),
      child: InkWell(
        onTap: () {
          Leader.push(
            context,
            NovelResultPage(word: tag.tag),
            icon: const Icon(Icons.search),
            title: Text(tag.tag),
          );
        },
        onLongPress: () {
          Leader.push(
            context,
            IllustLightingPage(id: tag.illust.id),
            icon: const Icon(Icons.image_outlined),
            title: Text('${I18n.of(context).illust_id}: ${tag.illust.id}'),
          );
        },
        child: Stack(
          fit: StackFit.expand,
          children: [
            PixivImage(tag.illust.imageUrls.squareMedium, fit: BoxFit.cover),
            DecoratedBox(
              decoration: BoxDecoration(
                gradient: LinearGradient(
                  begin: Alignment.topCenter,
                  end: Alignment.bottomCenter,
                  colors: [
                    Colors.transparent,
                    tokens.scrimDark,
                  ],
                  stops: const [0.35, 1.0],
                ),
              ),
            ),
            Align(
              alignment: Alignment.bottomCenter,
              child: Padding(
                padding: EdgeInsets.all(tokens.spacingSm),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(
                      '#${tag.tag}',
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        color: Colors.white,
                        fontSize: 13,
                        fontWeight: FontWeight.w600,
                      ),
                      textAlign: TextAlign.center,
                    ),
                    if (tag.translatedName != null &&
                        tag.translatedName!.isNotEmpty)
                      Text(
                        tag.translatedName!,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          color: Colors.white70,
                          fontSize: 11,
                        ),
                        textAlign: TextAlign.center,
                      ),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildHistoryChip(TagsPersist tag, BuildContext context) {
    return GestureDetector(
      onLongPress: () => _confirmDeleteTag(context, tag),
      child: InputChip(
        label: Text(tag.name),
        visualDensity: VisualDensity.compact,
        onPressed: () {
          Leader.push(
            context,
            NovelResultPage(
              word: tag.name,
              translatedName: tag.translatedName,
            ),
            icon: const Icon(Icons.search),
            title: Text(tag.name),
          );
        },
        onDeleted: tag.id != null ? () => tagHistoryStore.delete(tag.id!) : null,
      ),
    );
  }
}
